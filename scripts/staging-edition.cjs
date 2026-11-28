// Run inside the staging API container. Imports the application Prisma factory.
const { createHash, randomBytes } = require('node:crypto');
const { createPrismaClient } = require('/app/dist/src/platform/database/prisma-client.js');
const edition = [
  [
    'lua-tiet-kiem-nuoc',
    'Một ruộng lúa cần được tưới bao nhiêu?',
    'Tưới ngập khô xen kẽ đặt trọng tâm vào việc đo mực nước và chọn đúng thời điểm cấp nước trở lại.',
    'IRRI',
    'https://www.ricetoday.irri.org/guide-to-supporting-agricultural-ndc-implementation-ghg-mitigation-in-rice-production-in-vietnam/',
    'canh-tac',
    'dong-bang-song-cuu-long',
    'lua-gao',
    'rice-fields',
    [
      'Một ruộng lúa không nhất thiết phải giữ nước liên tục. Hướng dẫn của IRRI mô tả cách theo dõi mực nước trong ruộng và tưới trở lại vào thời điểm phù hợp, với mục tiêu sử dụng nước hiệu quả hơn.',
      'Điều kiện áp dụng phụ thuộc vào đất, giai đoạn sinh trưởng và khả năng điều tiết của hệ thống thủy lợi. Những ruộng lấy nước chung cần thống nhất lịch với tổ thủy nông trước khi thay đổi cách tưới.',
    ],
  ],
  [
    'doc-gia-ca-phe-ico',
    'Đọc giá cà phê thế giới qua chỉ số ICO',
    'Báo cáo tháng 10/2026 của ICO ghi nhận chỉ số giá tổng hợp bình quân 261,26 cent Mỹ mỗi pound.',
    'Tổ chức Cà phê Quốc tế',
    'https://ico.org/documents/cy2026-27/cmr-1026-e.pdf',
    'thi-truong',
    'tay-nguyen',
    'ca-phe',
    'coffee',
    [
      'Báo cáo tháng 10/2026 của Tổ chức Cà phê Quốc tế ghi nhận I-CIP bình quân 261,26 cent Mỹ mỗi pound, thấp hơn 0,3% so với tháng 9. Chỉ số được tính từ nhiều nhóm cà phê và phản ánh thị trường quốc tế.',
      'Khi đối chiếu với báo giá tại Tây Nguyên, cần xem riêng loại hạt, độ ẩm, tỷ giá và điều kiện giao nhận. Hai báo giá có thể biến động khác nhau ngay cả trong cùng một ngày.',
    ],
  ],
  [
    'luan-canh-lua-tom',
    'Lúa và tôm chia sẻ một thửa ruộng',
    'Tại vùng nước lợ, việc bố trí hai mùa sản xuất theo điều kiện nước mở ra thêm lựa chọn sinh kế.',
    'World Bank',
    'https://www.worldbank.org/en/news/feature/2022/11/11/half-a-world-apart-vietnam-and-the-sahel-face-climate-fueled-food-challenges',
    'thuy-san',
    'dong-bang-song-cuu-long',
    'tom',
    'fishing-boats',
    [
      'Một số hộ vùng ven biển đồng bằng sông Cửu Long canh tác lúa vào mùa mưa, khi có nước ngọt, và nuôi tôm vào mùa khô, khi độ mặn tăng. World Bank ghi nhận đây là một hướng thích ứng tại các khu vực có điều kiện phù hợp.',
      'Lịch luân canh cần bám nguồn nước từng vùng. Chất lượng nước và thời gian chuyển vụ ảnh hưởng cả vụ lúa lẫn vụ tôm.',
    ],
  ],
  [
    'doc-ban-tin-thuy-van',
    'Đọc bản tin mực nước trước khi lên lịch lấy nước',
    'Tên trạm, giờ quan trắc và xu thế mực nước là ba thông tin cần đối chiếu khi đọc bản tin thủy văn.',
    'Trung tâm Dự báo KTTV Quốc gia',
    'https://nchmf.gov.vn/kttvsite/vi-VN/1/ban-tin-canh-bao-du-bao-thuy-van-thoi-han-ngan-post55204.html',
    'thoi-tiet',
    'dong-bang-song-cuu-long',
    'lua-gao',
    'weather',
    [
      'Bản tin của Trung tâm Dự báo Khí tượng Thủy văn Quốc gia trình bày diễn biến theo trạm và lưu vực. Số liệu của mỗi trạm có mốc giờ cụ thể và cần đọc cùng khu vực phụ trách.',
      'Bài này giải thích cách đọc bản tin. Khi cần ra quyết định, kiểm tra bản tin mới nhất và thông báo vận hành cống tại địa phương.',
    ],
  ],
  [
    'nhat-ky-va-lo-thu-hoach',
    'Từ nhật ký đồng ruộng đến mã lô thu hoạch',
    'Mã lô giúp nối ngày thu hoạch với vùng trồng và các công đoạn đã được ghi lại.',
    'TraceViet',
    'https://traceviet.mae.gov.vn/api-docs.html',
    'cong-nghe',
    'dong-thap',
    'cay-an-trai',
    'orchard',
    [
      'Tài liệu tích hợp của TraceViet tách hai nhóm dữ liệu là nhật ký sản xuất và lô thu hoạch. Nhật ký ghi thời điểm và công đoạn. Lô thu hoạch có định danh riêng để liên kết với vùng trồng và đơn vị liên quan.',
      'Với tổ sản xuất, cách bắt đầu đơn giản là thống nhất cách đặt mã lô và tập trường phải điền. Các thùng đóng gói cần truy lại được đúng mã đã gắn từ lúc thu hoạch.',
    ],
  ],
  [
    'ho-so-vung-trong',
    'Chuẩn bị gì khi đăng ký mã vùng trồng?',
    'Thông tin vùng sản xuất, hồ sơ điện tử và nhật ký là những phần được khuyến nông hướng dẫn chuẩn bị.',
    'Trung tâm Khuyến nông Quốc gia',
    'https://khuyennongvn.gov.vn/hoat-dong-khuyen-nong/thong-tin-huan-luyen/khuyen-nong-huong-dan-trien-khai-quy-dinh-ve-ma-so-vung-trong-ma-so-co-so-dong-goi-32377.html',
    'chinh-sach',
    'can-tho',
    'cay-an-trai',
    'vegetable-garden',
    [
      'Trung tâm Khuyến nông Quốc gia giới thiệu các nội dung hỗ trợ cơ sở từ chuẩn bị hồ sơ, kê khai và đăng ký điện tử đến duy trì nhật ký sản xuất sau khi có mã.',
      'Hợp tác xã nên thống nhất người cập nhật thông tin và cách kiểm tra dữ liệu trước khi nộp. Yêu cầu cụ thể cho từng thị trường cần đối chiếu với cơ quan phụ trách tại địa phương.',
    ],
  ],
  [
    'gao-chat-luong-va-phat-thai',
    'Chuỗi lúa gạo phát thải thấp bắt đầu từ đâu?',
    'FAO đặt vấn đề phối hợp giữa kỹ thuật trên ruộng, tổ chức sản xuất và các đơn vị trong chuỗi lúa gạo.',
    'FAO Việt Nam',
    'https://www.fao.org/vietnam/news/detail/The-development-of-a-low-emission-and-high-quality-rice-sector-in-the-Mekong-River-Delta/en',
    'canh-tac',
    'dong-bang-song-cuu-long',
    'lua-gao',
    'harvest',
    [
      'FAO và các đối tác tại Việt Nam đã tổ chức tham vấn ở Cần Thơ về chuyển đổi ngành lúa gạo Đồng bằng sông Cửu Long. Một vấn đề được đặt ra là phối hợp điều chỉnh kỹ thuật canh tác với tổ chức sản xuất.',
      'Ở cấp tổ hợp tác, lịch mùa vụ, đầu mối điều phối nước và ghi chép có thể là các việc chuẩn bị chung. Điều này tạo điều kiện để đối chiếu hiệu quả giữa các vụ.',
    ],
  ],
  [
    'ca-tra-da-dang-thi-truong',
    'Cá tra Việt Nam và câu chuyện mở rộng thị trường',
    'FAO GLOBEFISH theo dõi vai trò của Brazil và các thị trường CPTPP trong thương mại cá tra.',
    'FAO GLOBEFISH',
    'https://www.fao.org/in-action/globefish/news-events/news/news-detail/brazil-and-cptpp-markets-drive-pangasius-trade-growth/en',
    'thuy-san',
    'an-giang',
    'ca-tra',
    'fishing-boats',
    [
      'FAO GLOBEFISH phân tích xu hướng đa dạng thị trường xuất khẩu cá tra trong báo cáo về thương mại năm 2025. Brazil và một số thị trường trong CPTPP được nêu như những điểm đến quan trọng.',
      'Thông tin thương mại giúp nhìn ra nhu cầu ở từng thị trường. Với hộ nuôi, giá tại ao còn phụ thuộc quy cỡ, hợp đồng và thời điểm giao hàng.',
    ],
  ],
  [
    'nuoc-man-va-ke-hoach-vu',
    'Vì sao độ mặn cần được theo dõi theo từng điểm lấy nước?',
    'Vị trí cửa lấy nước và mùa vụ quyết định thông tin nào hữu ích cho một vùng sản xuất.',
    'World Bank',
    'https://www.worldbank.org/en/news/press-release/2025/12/17/world-bank-report-charts-a-sustainable-pathway-for-viet-nam-s-mekong-delta',
    'thoi-tiet',
    'dong-bang-song-cuu-long',
    'lua-gao',
    'weather',
    [
      'Báo cáo của World Bank về sinh kế đồng bằng nêu hạn và xâm nhập mặn như các áp lực lặp lại đối với thu nhập nông hộ. Mức độ ảnh hưởng khác nhau giữa vùng nước ngọt và vùng ven biển.',
      'Khi lập kế hoạch mùa vụ, hãy đọc bản tin theo khu vực và giờ dự báo, đồng thời đối chiếu với kết quả đo tại cửa lấy nước và hướng dẫn của địa phương.',
    ],
  ],
  [
    'tra-cuu-xuat-khau-ca-phe',
    'Xem luồng xuất khẩu cà phê theo nước mua',
    'Bộ dữ liệu của ICO cho phép đọc thương mại theo nguồn hàng, thị trường đến và kỳ thống kê.',
    'Tổ chức Cà phê Quốc tế',
    'https://ico.org/what-we-do/world-coffee-statistics-database/',
    'thi-truong',
    'tay-nguyen',
    'ca-phe',
    'coffee',
    [
      'Cơ sở dữ liệu của ICO phân loại luồng cà phê theo nước xuất xứ và thị trường nhận, cùng các chỉ tiêu sản lượng, tiêu thụ và giá.',
      'Khi so sánh số liệu, cần kiểm tra đơn vị và kỳ thống kê. Năm cà phê có thể không trùng năm dương lịch, và dữ liệu thương mại không mô tả trực tiếp giá mua tại vườn.',
    ],
  ],
  [
    'ghi-chep-ao-nuoi',
    'Nhật ký số có ích gì cho người nuôi tôm?',
    'Những bản ghi được nhập đều giúp người nuôi dễ đối chiếu tình trạng ao giữa các ngày.',
    'FAO Family Farming',
    'https://www.fao.org/family-farming/detail/en/c/1742542/',
    'cong-nghe',
    'dong-bang-song-cuu-long',
    'tom',
    'farmer',
    [
      'Một nghiên cứu được FAO giới thiệu xem xét vai trò của công cụ số trong nuôi tôm ở đồng bằng sông Cửu Long. Ghi chép giúp đặt các lần đo và thay đổi trong ao vào cùng trục thời gian.',
      'Một nhật ký đơn giản có thể ghi thời điểm, ao nuôi và công việc đã thực hiện. Nên thống nhất ai ghi dữ liệu và ai kiểm tra các bản ghi còn trống.',
    ],
  ],
  [
    'quy-hoach-theo-dieu-kien-nuoc',
    'Đọc định hướng thích ứng vùng đồng bằng qua Nghị quyết 120',
    'Nghị quyết đặt việc tổ chức sản xuất trong mối liên hệ với nước, hệ sinh thái và sinh kế.',
    'FAOLEX',
    'https://www.fao.org/faolex/en/documents/LEX-FAOC245836/resolution-no-120-nq-cp-on-sustainable-and-climate-resilient-vnm-2017',
    'chinh-sach',
    'dong-bang-song-cuu-long',
    'lua-gao',
    'fields',
    [
      'Nghị quyết 120/NQ-CP là điểm tham chiếu cho phát triển bền vững Đồng bằng sông Cửu Long trong điều kiện khí hậu thay đổi. Tài liệu nêu cách tiếp cận theo điều kiện tự nhiên và quản lý tổng hợp tài nguyên nước.',
      'Khi đọc kế hoạch của địa phương, có thể đối chiếu vị trí vùng trồng với phân vùng thủy văn và hạ tầng được quy hoạch. Các nội dung thực hiện cần kiểm tra trong văn bản địa phương tương ứng.',
    ],
  ],
  [
    'da-dang-sinh-ke-dong-bang',
    'Đa dạng cây trồng để giảm phụ thuộc vào một vụ',
    'Một số mô hình thích ứng ở đồng bằng kết hợp thay đổi cơ cấu sản xuất với hạ tầng nước.',
    'World Bank',
    'https://www.worldbank.org/en/news/feature/2021/10/21/for-mekong-delta-farmers-diversification-is-the-key-to-climate-resilience',
    'canh-tac',
    'vinh-long',
    'cay-an-trai',
    'orchard-prototype',
    [
      'World Bank ghi nhận các hộ tại đồng bằng đã thử chuyển sang cây trồng và mô hình sinh kế khác trong những vùng chịu biến động nước. Các ví dụ cho thấy vai trò của hạ tầng, tư vấn và việc phối hợp giữa các hộ.',
      'Trước khi thay đổi diện tích lớn, tổ sản xuất có thể xem điều kiện đất, đầu ra và khả năng tiếp cận nước theo từng mùa. Mô hình phù hợp với một khu vực có thể cần điều chỉnh khi chuyển sang khu vực khác.',
    ],
  ],
  [
    'chuoi-gia-tri-ca-phe',
    'Cà phê bền vững cần hồ sơ đến đâu?',
    'Dự án của FAO tại Việt Nam gắn tiếp cận thị trường với năng lực ghi nhận thông tin chuỗi cung ứng.',
    'FAO',
    'https://www.fao.org/in-action/forest-landscape-restoration-mechanism/resources/projects/project-detail/viet-nam---restoration-for-resilience-and-recovery-of-sustainable-agrifood-systems/en',
    'thi-truong',
    'tay-nguyen',
    'ca-phe',
    'farmer',
    [
      'Dự án phục hồi hệ thống nông nghiệp của FAO tại Việt Nam đề cập tăng cường liên kết thị trường cho nhóm sản xuất, trong đó có cà phê, thông qua đào tạo và ghi nhận dữ liệu chuỗi cung ứng.',
      'Với một hợp tác xã, hồ sơ có thể bắt đầu bằng thông tin hộ cung ứng, vườn và lô giao nhận. Cách lưu trữ nên hỗ trợ đối chiếu lại nguồn gốc của từng lô khi có yêu cầu.',
    ],
  ],
  [
    'ma-qr-va-du-lieu-lo',
    'Một tem truy xuất nên dẫn đến thông tin nào?',
    'Cổng truy xuất của Bộ cung cấp cách tra cứu bằng mã sản phẩm và số lô đóng gói.',
    'Bộ Nông nghiệp và Môi trường',
    'https://mae.txng.gov.vn/home',
    'cong-nghe',
    'can-tho',
    'rau-mau',
    'vegetable-garden',
    [
      'Hệ thống thử nghiệm của Bộ Nông nghiệp và Môi trường cho phép tìm theo mã sản phẩm và số lô đóng gói. Khi kiểm tra tem của cơ sở, nên đối chiếu thông tin hiển thị với sản phẩm đang cầm trên tay.',
      'Các trường dễ đối chiếu gồm tên sản phẩm, cơ sở, mã lô và nội dung ghi nhận. Kiểm tra trải nghiệm bằng điện thoại trước khi in tem hàng loạt giúp phát hiện mã khó quét hoặc dữ liệu chưa đầy đủ.',
    ],
  ],
  [
    'ca-tra-so-lieu-theo-quy',
    'Theo dõi thị trường cá tra theo quý',
    'Trang phân tích của FAO GLOBEFISH tập hợp báo cáo cá tra theo từng kỳ, hỗ trợ so sánh xu hướng.',
    'FAO GLOBEFISH',
    'https://www.fao.org/in-action/globefish/species-analysis/pangasius/en',
    'thuy-san',
    'dong-thap',
    'ca-tra',
    'fishing-boats',
    [
      'Trang chuyên đề cá tra của GLOBEFISH tập hợp các kỳ phân tích thương mại. Các báo cáo có thể dùng để so sánh thay đổi về nhóm thị trường, thời gian và nguồn cung.',
      'Khi dùng báo cáo, hãy đọc cùng kỳ năm trước để nhận biết yếu tố mùa vụ. So sánh theo cùng đơn vị và phân biệt giá xuất khẩu với giá mà người nuôi nhận được.',
    ],
  ],
];

const hash = (value) => createHash('sha256').update(JSON.stringify(value)).digest('hex');
const prefix = 'tham-khao-';
const referenceRegions = [
  ['dong-bang-song-cuu-long', 'Đồng bằng sông Cửu Long', 'AGRIDO-MEKONG'],
  ['tay-nguyen', 'Tây Nguyên', 'AGRIDO-TAY-NGUYEN'],
  ['dong-thap', 'Đồng Tháp', 'AGRIDO-DONG-THAP'],
  ['an-giang', 'An Giang', 'AGRIDO-AN-GIANG'],
  ['vinh-long', 'Vĩnh Long', 'AGRIDO-VINH-LONG'],
  ['can-tho', 'Cần Thơ', 'AGRIDO-CAN-THO'],
];
const referenceTopics = [
  ['canh-tac', 'Canh tác'],
  ['thi-truong', 'Thị trường'],
  ['thuy-san', 'Thủy sản'],
  ['thoi-tiet', 'Thời tiết'],
  ['cong-nghe', 'Công nghệ'],
  ['chinh-sach', 'Chính sách'],
];
const referenceCommodities = [
  ['lua-gao', 'Lúa gạo'],
  ['ca-phe', 'Cà phê'],
  ['tom', 'Tôm'],
  ['ca-tra', 'Cá tra'],
  ['cay-an-trai', 'Cây ăn trái'],
  ['rau-mau', 'Rau màu'],
];

async function seed(db) {
  const taxonomy = { region: new Map(), topic: new Map(), commodity: new Map() };
  for (const [slug, name, code] of referenceRegions) {
    const row = await db.region.upsert({
      where: { slug },
      update: {},
      create: { slug, name, code },
    });
    taxonomy.region.set(slug, row.id);
  }
  for (const [kind, values] of [
    ['topic', referenceTopics],
    ['commodity', referenceCommodities],
  ]) {
    for (const [slug, name] of values) {
      const row = await db[kind].upsert({ where: { slug }, update: {}, create: { slug, name } });
      taxonomy[kind].set(slug, row.id);
    }
  }

  const revisions = new Map();
  for (const [index, row] of edition.entries()) {
    const [
      key,
      title,
      summary,
      publisher,
      originalUrl,
      topic,
      region,
      commodity,
      photo,
      paragraphs,
    ] = row;
    const slug = prefix + key;
    const previous = await db.article.findUnique({
      where: { slug },
      include: { publications: { where: { withdrawnAt: null }, take: 1 } },
    });
    if (previous) {
      if (previous.publications[0]) revisions.set(key, previous.publications[0].articleRevisionId);
      continue;
    }

    const bodyText = paragraphs.join('\n\n');
    const contentHash = hash([
      title,
      summary,
      bodyText,
      topic,
      region,
      commodity,
      photo,
      originalUrl,
    ]);
    const publishedAt = new Date(Date.now() - index * 1000);
    const revision = await db.$transaction(async (tx) => {
      const url = new URL(originalUrl);
      const sourceSlug = 'editorial-' + hash([publisher, url.hostname]).slice(0, 16);
      const source = await tx.source.upsert({
        where: { slug: sourceSlug },
        update: {},
        create: {
          slug: sourceSlug,
          name: publisher,
          homepageUrl: url.origin,
          type: 'HTML',
          connectorKey: 'editorial-reference-v1',
        },
      });
      const record = await tx.sourceRecord.create({
        data: {
          sourceId: source.id,
          externalKey: slug,
          canonicalUrl: originalUrl,
          canonicalUrlHash: hash(originalUrl),
        },
      });
      const snapshot = await tx.sourceRevision.create({
        data: {
          sourceRecordId: record.id,
          title,
          bodyText,
          originalUrl,
          languageCode: 'vi',
          contentHash,
          metadata: {
            kind: 'EDITORIAL_REFERENCE',
            editorialLanguage: 'vi',
            imageIsIllustrative: true,
          },
        },
      });
      await tx.sourceRecord.update({
        where: { id: record.id },
        data: { latestRevisionId: snapshot.id },
      });
      const article = await tx.article.create({ data: { slug, sourceRecordId: record.id } });
      const draft = await tx.articleRevision.create({
        data: {
          articleId: article.id,
          sourceRecordId: record.id,
          sourceRevisionId: snapshot.id,
          version: 1,
          title,
          summary,
          bodyText,
          searchText: title + ' ' + summary + ' ' + bodyText,
          contentHash,
          classificationStatus: 'CLASSIFIED',
          imageUrl: '/images/' + photo + '.jpg',
          topics: { create: { topicId: taxonomy.topic.get(topic) } },
          regions: { create: { regionId: taxonomy.region.get(region) } },
          commodities: { create: { commodityId: taxonomy.commodity.get(commodity) } },
        },
      });
      await tx.articleRevision.update({
        where: { id: draft.id },
        data: { reviewStatus: 'APPROVED' },
      });
      const approval = await tx.articleApproval.create({
        data: { articleRevisionId: draft.id, contentHash },
      });
      await tx.articlePublication.create({
        data: {
          articleId: article.id,
          articleRevisionId: draft.id,
          approvalId: approval.id,
          contentHash,
          publishedAt,
        },
      });
      await tx.auditEvent.create({
        data: {
          entityType: 'Article',
          entityId: article.id,
          actorLabel: 'Staging editorial import',
          action: 'article.published',
          metadata: { revisionId: draft.id, provenance: originalUrl },
        },
      });
      return draft;
    });
    revisions.set(key, revision.id);
  }
  console.log('Editorial references available: ' + revisions.size);
  return revisions;
}

async function buildIssues(db, revisions) {
  const briefs = [
    {
      date: '2026-11-29',
      edition: 'MORNING',
      title: 'Đọc thị trường cà phê',
      keys: ['doc-gia-ca-phe-ico', 'tra-cuu-xuat-khau-ca-phe', 'chuoi-gia-tri-ca-phe'],
      scope: {
        regionSlugs: ['tay-nguyen'],
        commoditySlugs: ['ca-phe'],
        topicSlugs: ['thi-truong'],
      },
    },
    {
      date: '2026-11-29',
      edition: 'AFTERNOON',
      title: 'Giữ nước cho một mùa lúa',
      keys: ['lua-tiet-kiem-nuoc', 'doc-ban-tin-thuy-van', 'gao-chat-luong-va-phat-thai'],
      scope: {
        regionSlugs: ['dong-bang-song-cuu-long'],
        commoditySlugs: ['lua-gao'],
        topicSlugs: ['canh-tac', 'thoi-tiet'],
      },
    },
  ];
  const api = 'http://127.0.0.1:4000/api/v1/';
  let token;
  let operator;
  async function request(path, expected, body, key) {
    const res = await fetch(api + path, {
      method: body === undefined ? 'GET' : 'POST',
      headers: {
        ...(body === undefined ? {} : { 'content-type': 'application/json' }),
        ...(token ? { authorization: 'Bearer ' + token } : {}),
        ...(key ? { 'idempotency-key': key } : {}),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(15_000),
    });
    if (res.status !== expected)
      throw Error(
        path + ' returned ' + res.status + ' (request ' + res.headers.get('x-request-id') + ')',
      );
    return res.json();
  }
  async function complete(id) {
    for (let attempt = 0; attempt < 40; attempt++) {
      const job = await request('editorial/briefing-jobs/' + id, 200);
      if (job.status === 'SUCCEEDED') return;
      if (['FAILED', 'CANCELLED'].includes(job.status))
        throw Error(job.type + ' ' + job.status + ' ' + job.errorCode);
      await new Promise((resolve) => setTimeout(resolve, 1200));
    }
    throw Error('Briefing worker timed out');
  }
  try {
    for (const issue of briefs) {
      const existing = await db.briefingRevision.findFirst({
        where: { title: issue.title, briefing: { publications: { some: { withdrawnAt: null } } } },
        select: { id: true },
      });
      if (existing) continue;
      if (!operator) {
        const account = await request('auth/register', 201, {
          email: 'agri-edition-' + randomBytes(6).toString('hex') + '@example.test',
          password: randomBytes(24).toString('base64url'),
          displayName: 'AgriDo Editorial Import',
        });
        operator = account.user.id;
        token = account.token;
        await db.userRole.create({ data: { userId: operator, role: 'EDITOR' } });
      }
      const sourceIds = issue.keys.map((key) => revisions.get(key));
      if (sourceIds.some((id) => !id)) throw Error('A briefing source is unavailable');
      const hashKey = hash(issue.title).slice(0, 12);
      const accepted = await request(
        'editorial/briefings/draft-jobs',
        202,
        {
          ...issue.scope,
          editionDate: issue.date,
          edition: issue.edition,
          articleRevisionIds: sourceIds,
        },
        'editorial-edition-' + hashKey,
      );
      await complete(accepted.jobId);
      const path = 'editorial/briefings/' + accepted.briefingId;
      const draft = await request(path, 200);
      const edited = await request(path + '/revisions', 201, {
        expectedVersion: draft.lockVersion,
        baseRevisionId: draft.latestRevision.id,
        title: issue.title,
        segments: issue.keys.map((key, index) => {
          const article = edition.find((row) => row[0] === key);
          return { text: article[1] + '. ' + article[2], articleRevisionIds: [sourceIds[index]] };
        }),
      });
      await request('briefings/' + accepted.briefingId + '/approve', 200, {
        expectedVersion: edited.lockVersion,
      });
      const audio = await request(
        path + '/audio',
        202,
        {
          expectedVersion: edited.lockVersion + 1,
          revisionId: edited.revisionId,
        },
        'editorial-voice-' + hashKey,
      );
      await complete(audio.jobId);
      await request(path + '/publications', 201, {
        expectedVersion: edited.lockVersion + 1,
        revisionId: edited.revisionId,
        audioAssetId: audio.audioAssetId,
      });
      console.log('Published audio: ' + draft.slug);
    }
  } finally {
    if (operator) {
      await db.$transaction([
        db.session.updateMany({
          where: { userId: operator, revokedAt: null },
          data: { revokedAt: new Date() },
        }),
        db.user.update({ where: { id: operator }, data: { status: 'ARCHIVED' } }),
      ]);
    }
  }
}

async function main() {
  if (process.env.AGRIDO_ENVIRONMENT !== 'staging' || process.env.AGRIDO_TEST_ADAPTERS !== '1')
    throw Error('This editorial edition is only for staging');
  const db = createPrismaClient();
  try {
    const revisions = await seed(db);
    await buildIssues(db, revisions);
  } finally {
    await db.$disconnect();
  }
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
